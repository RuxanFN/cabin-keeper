extends Node
## Autoload Liquids: every open drink and bowl of soup that enters the tree (KINDS, by its mesh's name) sloshes in its cup, whoever holds it:
## the keeper, a guest, the postman, someone in town, the car. Real sloshing in a round cup, kept to a few waves:
## - the main one, side to side (`dev`), rings at the pace a cup that size has: fast in a mug, slow in a bowl. Walking, stopping, turning and
##   landing push it (the keeper's walk through their arm, `Arm`); it never climbs over the rim (`_soft`);
## - a two-sided wave and a ring from the middle, small, from the same jolts, so the surface is not a flat plate;
## - it stays level when the cup is tipped to drink, sinking as far as the rim would spill it;
## - it is left behind when the cup turns, and swirls on when the cup stops. Marshmallows and the soup's vegetables drift, bump and turn with it,
##   each on its own.
## shaders/liquid.gdshader bends the clay models' own surface to it. The pot on the hearth has its own (soup_pot.gd).

const SHADER := preload("res://shaders/liquid.gdshader")
## r: the surface's radius; free: from it up to the rim; deep: down to the cup's floor; wall: how much wider the cup gets per metre up; damp: how
## soon it settles (thick things soon); y: where the model stands with a full cup; hold: how far (rad) it swirls at most, for what is stuck fast in it.
const KINDS := {
	"SoupTop": {"r": 0.0885, "free": 0.018, "deep": 0.036, "wall": 0.7, "damp": 0.10, "y": 0.058, "rough": 0.2},
	"CocoaTop": {"r": 0.0402, "free": 0.0125, "deep": 0.074, "wall": 0.05, "damp": 0.06, "rough": 0.24},
	"CupTea": {"r": 0.0395, "free": 0.0155, "deep": 0.05, "wall": 0.0, "damp": 0.045, "rough": 0.12},
	"dinercoffee_fill": {"r": 0.035, "free": 0.011, "deep": 0.064, "wall": 0.05, "damp": 0.045, "rough": 0.12},
	"cafecoffee_fill": {"r": 0.035, "free": 0.011, "deep": 0.064, "wall": 0.05, "damp": 0.045, "rough": 0.12},
	"cappuccino_fill": {"r": 0.0422, "free": 0.007, "deep": 0.05, "wall": 0.3, "damp": 0.09, "rough": 0.4},
	"cocoa_fill": {"r": 0.0402, "free": 0.0142, "deep": 0.068, "wall": 0.05, "damp": 0.06, "y": -0.0064, "rough": 0.24},
	"CoffeeTop1": {"r": 0.0353, "free": 0.0135, "deep": 0.043, "wall": 0.02, "damp": 0.045, "rough": 0.12},   # the tray of two (Treat_coffee)
	"CoffeeTop2": {"r": 0.0353, "free": 0.0135, "deep": 0.043, "wall": 0.02, "damp": 0.045, "rough": 0.12},
	"PailWater": {"r": 0.131, "free": 0.05, "deep": 0.17, "wall": 0.12, "damp": 0.05, "y": 0.185, "rough": 0.08},   # the fish pail (fish_pail.gd)
	"chili_fill": {"r": 0.053, "free": 0.010, "deep": 0.033, "wall": 0.5, "damp": 0.16, "hold": 0.1, "rough": 0.24},
}
const SPOON := [Vector2(0.0, 0.0075), Vector2(0.04, -0.011)]   ## where the bowl's spoon stands in the soup (build_clay_soup.py `tip`, `over`)
const G := 9.8
const SPREAD := 0.014    ## m of open soup the vegetables like round them
const PUSH := 0.7        ## how much of a real jolt gets through: at 1 every stop would spill
const PACE := 0.85       ## of the real pace, a little easier on the eye
const FAR := 9.0         ## m from the eye: past this it lies still
const STEP := 1.0 / 120.0
const ARM := 0.16        ## s, how softly the keeper's arm takes up their walk
const GIVE := 0.18       ## and how much of it reaches what they hold: at 1 a step pins it to the rim

static var _mats := {}
static var _pieces := {}   ## mesh: _split's answer
var cups: Array[Cup] = []
var _wave_wait := 0.0
var _arm := Arm.new()


## WASD goes from still to full speed in one frame, which threw a held drink at its rim, where a turn of the mouse only rolls it. A real arm gives:
## what is held takes up the walk along the ground softly. Turns, tips and landings reach it as they are.
class Arm:
	var _eye := Vector3.INF
	var _at := Vector3.ZERO
	var _v := Vector3.ZERO
	var jumped := false      ## moved by the game this frame, not walked

	## What to add to the eye's place for the hand to move as an arm carries it.
	func follow(eye: Vector3, dt: float) -> Vector3:
		jumped = _eye == Vector3.INF or eye.distance_to(_eye) > 1.0
		if jumped:
			_at = eye
			_v = Vector3.ZERO
		_eye = eye
		var n := ceili(dt / STEP)
		var h := dt / n
		for i in n:
			_v += ((eye - _at) / ARM - 2.0 * _v) / ARM * h
			_at += _v * h
		return Vector3(_at.x * GIVE - eye.x, 0.0, _at.z * GIVE - eye.z)


class Cup:
	var mi: MeshInstance3D
	var bits: Array[MeshInstance3D] = []   ## drawn with the same waves
	var K: Dictionary
	var dev := Vector2.ZERO      ## the slosh, as a slope (x, z of the cup)
	var sounding := false
	var dev_v := Vector2.ZERO
	var two := Vector2.ZERO      ## the two-sided wave and the ring, in m at the wall
	var two_v := Vector2.ZERO
	var ring := 0.0
	var ring_v := 0.0
	var spin := 0.0              ## rad/s, how fast the liquid turns, against the world
	var swirl := 0.0             ## rad, how far it has turned in the cup
	var level := Vector2.ZERO    ## the slope that is level in the world
	var show := Vector2.ZERO     ## `dev` as drawn, kept under the rim
	var sunk := 0.0
	var p := PackedVector2Array()     ## what floats in it: where each is (from the middle, m), how it moves, its turn, its size
	var v := PackedVector2Array()
	var a := PackedFloat32Array()
	var rad := PackedFloat32Array()
	var mid := PackedVector3Array()   ## each one's middle in the model
	var mallows: Array[Node3D] = []   ## they are nodes of their own; the soup's vegetables are one mesh, moved by the shader:
	var stew: ShaderMaterial          ## the vegetables' material
	var spoon: Node3D
	var _calm := 0.0             ## s since anything stirred them
	var _was := Transform3D()
	var _vel := Vector3.ZERO
	var _fresh := true

	## `v` as it is while small, and never longer than `most`.
	static func _soft(v: Vector2, most: float) -> Vector2:
		return v / sqrt(1.0 + v.length_squared() / (most * most))

	func reset() -> void:
		_fresh = true

	## The surface over `p` (m from the middle), as in the shader.
	func height(p: Vector2) -> float:
		var q := p / float(K.r)
		var r2 := minf(q.length_squared(), 1.0)
		return sunk + level.dot(p) + show.dot(p) * (1.5 - 0.5 * r2) + ring * (1.0 - 2.0 * r2) + two.x * (q.x * q.x - q.y * q.y) + two.y * 2.0 * q.x * q.y

	## `xf`: the cup in the world, `up`: the world's up as the cup is drawn, `k`: its size against the model's.
	func step(xf: Transform3D, up: Vector3, k: float, dt: float) -> void:
		var b := xf.basis.orthonormalized()
		if _fresh or xf.origin.distance_to(_was.origin) > 1.0:   # new in the hand, or moved by the game: nothing threw it
			_fresh = false
			sounding = false
			_was = Transform3D(b, xf.origin)
			_vel = Vector3.ZERO
			dev = Vector2.ZERO
			dev_v = Vector2.ZERO
			two_v = Vector2.ZERO
			ring_v = 0.0
			spin = 0.0
		var r: float = K.r * k
		var vel := _vel.lerp((xf.origin - _was.origin) / dt, 1.0 - exp(-dt * 30.0))
		# in the hand, `up` leans with your look: turned to match, or the bob of your steps would push it sideways when you look down
		var dv := (b.inverse() * (Quaternion(Vector3.UP, up) * (vel - _vel))).limit_length(1.5)
		var x: Vector3 = _was.basis.inverse() * b.x
		var yaw := atan2(-x.z, x.x)
		_vel = vel
		_was = Transform3D(b, xf.origin)
		var n := b.inverse() * up
		level = -Vector2(n.x, n.z) / maxf(n.y, 0.3)
		dev = dev.rotated(yaw)   # the wave keeps its way through the world as the cup turns under it (Vector2's y is the cup's z)
		dev_v = dev_v.rotated(yaw)
		# a wave of wave number q over a depth d: w^2 = g q tanh(q d); 1.841, 3.054 and 3.832 over r are the round cup's first three
		var q1 := 1.841 / r
		var t1 := tanh(q1 * float(K.deep) * k)
		var w1 := sqrt(G * q1 * t1) * PACE
		var w2 := sqrt(G * 3.054 / r) * PACE
		var w0 := sqrt(G * 3.832 / r) * PACE
		var z: float = K.damp
		var push := Vector2(dv.x, dv.z)
		dev_v -= push * q1 * t1 * PUSH
		if push.length() > 0.0001:
			two_v += Vector2(push.x * push.x - push.y * push.y, 2.0 * push.x * push.y) / push.length() * 0.10
		ring_v -= dv.y * 0.12
		var steps := maxi(1, ceili(dt / STEP))
		var h := dt / steps
		for i in steps:
			dev_v += (-dev * w1 * w1 - dev_v * 2.0 * z * w1) * h
			dev += dev_v * h
			two_v += (-two * w2 * w2 - two_v * 3.0 * z * w2) * h
			two += two_v * h
			ring_v += (-ring * w0 * w0 - ring_v * 3.0 * z * w0) * h
			ring += ring_v * h
		# under the rim: what a tipped cup would spill has gone down instead
		var gone: float = float(K.get("y", 0.0)) - mi.position.y
		var free: float = K.free + maxf(gone, 0.0)
		var high := level.length() * float(K.r)
		sunk = minf(0.0, free * 0.5 - high)   # half the room is always the wave's
		var room := free - sunk - high
		dev = dev.limit_length(1.8 * room / float(K.r))   # a wild shake settles as soon as a hard one
		show = _soft(dev, 0.75 * room / float(K.r))
		two = two.limit_length(0.12 * room)
		ring = clampf(ring, -0.14 * room, 0.14 * room)
		# turning
		var omega := yaw / dt
		spin = lerpf(spin, omega, 1.0 - exp(-dt * (0.5 + 12.0 * z)))
		var turned := (spin - omega) * dt
		swirl = wrapf(swirl + turned, -PI, PI)
		if K.has("hold"):
			swirl = float(K.hold) * tanh((swirl * exp(-dt * 0.8)) / float(K.hold))
		if not p.is_empty():
			_drift(turned, dt)

	## What floats goes where the liquid under it goes: round with it, and up the side it runs to, small things sooner than big ones. They keep off
	## each other, the wall and the spoon.
	func _drift(turned: float, dt: float) -> void:
		var run := dev_v.limit_length(4.0) * float(K.r) * 0.5
		var n := p.size()
		_calm = _calm + dt if absf(turned) < 0.0002 and run.length() < 0.0008 else 0.0
		if _calm > 6.0:
			return
		for i in n:
			v[i] = v[i].lerp(run, 1.0 - exp(-dt * 0.11 / rad[i]))
			var slip := clampf(1.25 - rad[i] * 18.0, 0.6, 1.0)
			p[i] = p[i].rotated(-turned * slip) + v[i] * dt
			a[i] += turned * slip + v[i].cross(p[i]) * dt * 60.0
		for i in n:
			for j in i:
				var d := p[i] - p[j]
				var gap := rad[i] + rad[j]
				var l2 := d.length_squared()
				if l2 < gap * gap and l2 > 0.0:
					var l := sqrt(l2)
					var share := rad[j] / gap   # the smaller one gives way
					var out := d * ((gap - l) / l * minf(1.0, dt * 25.0))
					p[i] += out * share
					p[j] -= out * (1.0 - share)
				elif l2 < (gap + SPREAD) * (gap + SPREAD):   # bunched up, they ease apart again
					var out := d / sqrt(l2) * (0.005 * dt)
					p[i] += out
					p[j] -= out
			if spoon and spoon.visible:
				var on := Geometry2D.get_closest_point_to_segment(p[i], SPOON[0], SPOON[1])
				var d := p[i] - on
				var l := d.length()
				if l < rad[i] * 0.8 + 0.005 and l > 0.0:
					p[i] += d * ((rad[i] * 0.8 + 0.005 - l) / l * minf(1.0, dt * 25.0))
			p[i] = p[i].limit_length(float(K.r) * 0.97 - rad[i])

	## The slope of the surface at `at`.
	func slope(at: Vector2) -> Vector2:
		var e := 0.004
		return Vector2(height(at + Vector2(e, 0)) - height(at - Vector2(e, 0)), height(at + Vector2(0, e)) - height(at - Vector2(0, e))) / (2.0 * e)

	func draw() -> void:
		for m in bits:
			m.set_instance_shader_parameter("lean", Vector4(level.x, level.y, show.x, show.y))
			m.set_instance_shader_parameter("wave", Vector4(ring, two.x, two.y, sunk))
			m.set_instance_shader_parameter("swirl", swirl)
		if mallows.is_empty():
			if stew:
				var at := PackedVector4Array()
				for i in p.size():
					at.append(Vector4(p[i].x, p[i].y, a[i], 0.0))
				stew.set_shader_parameter("pieces", at)
			return
		for i in p.size():
			var g := slope(p[i])
			var tip := Basis(Quaternion(Vector3.UP, Vector3(-g.x, 1.0, -g.y).normalized())) * Basis(Vector3.UP, a[i])
			mallows[i].transform = Transform3D(tip, Vector3(p[i].x, mid[i].y + height(p[i]), p[i].y) - tip * mid[i])


func _ready() -> void:
	process_priority = 1000   # after whatever moves the cups
	get_tree().node_added.connect(_added)


func _added(n: Node) -> void:
	if n is MeshInstance3D and KINDS.has(String(n.name)):
		_fill.call_deferred(n.get_instance_id())   # once its maker has given the soup its colour


func _fill(id: int) -> void:
	var mi := instance_from_id(id) as MeshInstance3D
	if mi == null or not mi.is_inside_tree() or mi.has_meta("liquid"):
		return
	mi.set_meta("liquid", true)
	var c := Cup.new()
	c.mi = mi
	c.K = KINDS[String(mi.name)]
	_dress(c, mi, c.K.rough)
	for m in mi.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).begins_with("Mallow"):
			c.mallows.append(m)
			var box: AABB = m.mesh.get_aabb()
			c.mid.append(box.get_center())
			c.rad.append(0.0112)
		elif m.name == "SoupBits":
			c.spoon = mi.get_parent().get_node_or_null("Spoon")
			_stew(c, m)
	for at in c.mid:
		c.p.append(Vector2(at.x, at.z))
		c.v.append(Vector2.ZERO)
		c.a.append(0.0)
	cups.append(c)


func _dress(c: Cup, mi: MeshInstance3D, rough: float) -> void:
	c.bits.append(mi)
	mi.extra_cull_margin = 0.05
	for i in mi.mesh.get_surface_count():
		var over := mi.get_surface_override_material(i) as BaseMaterial3D   # a soup tinted for its dish
		var src := (over if over else mi.mesh.surface_get_material(i)) as BaseMaterial3D
		var key := [src, c.K.r, rough]
		var m: ShaderMaterial = null if over else _mats.get(key)
		if m == null:
			m = ShaderMaterial.new()
			m.resource_name = src.resource_name
			m.shader = SHADER
			m.set_shader_parameter("albedo_tex", src.albedo_texture)
			m.set_shader_parameter("normal_tex", src.normal_texture)
			m.set_shader_parameter("tint", src.albedo_color)
			m.set_shader_parameter("rough", rough)
			m.set_shader_parameter("radius", c.K.r)
			m.set_shader_parameter("wall", c.K.wall)
			m.set_shader_parameter("deep", c.K.deep)
			if not over:
				_mats[key] = m
		mi.set_surface_override_material(i, m)


## The vegetables: one mesh still, each piece with its number in UV2, so the shader can put it where `Cup.p` has it.
func _stew(c: Cup, mi: MeshInstance3D) -> void:
	if not _pieces.has(mi.mesh):
		_pieces[mi.mesh] = _split(mi.mesh)
	var S: Dictionary = _pieces[mi.mesh]
	_dress(c, mi, 0.45)
	c.stew = mi.get_surface_override_material(0).duplicate()
	mi.mesh = S.mesh
	mi.set_surface_override_material(0, c.stew)
	var home := PackedVector2Array()
	for at: Vector3 in S.mid:
		home.append(Vector2(at.x, at.z))
	c.mid = S.mid
	c.rad = S.rad
	c.stew.set_shader_parameter("loose", true)
	c.stew.set_shader_parameter("home", home)


## Takes a mesh apart into the pieces that touch nowhere: {mesh, mid, rad}.
static func _split(from: Mesh) -> Dictionary:
	var A := from.surface_get_arrays(0)
	var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
	var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
	var first := {}   # corners at one place are one corner, whatever their UVs
	var up := PackedInt32Array()
	for i in P.size():
		up.append(first.get_or_add(P[i].snappedf(0.00001), i))
	var top := func(i: int) -> int:
		while up[i] != i:
			i = up[i]
		return i
	for t in range(0, I.size(), 3):
		var a: int = top.call(I[t])
		for k in [1, 2]:
			var b: int = top.call(I[t + k])
			up[maxi(a, b)] = mini(a, b)
			a = mini(a, b)
	var num := {}
	var boxes: Array[AABB] = []
	var uv2 := PackedVector2Array()
	for i in P.size():
		var r: int = top.call(i)
		if not num.has(r):
			num[r] = boxes.size()
			boxes.append(AABB(P[i], Vector3.ZERO))
		boxes[num[r]] = boxes[num[r]].expand(P[i])
		uv2.append(Vector2(num[r], 0))
	assert(boxes.size() <= 24, "more pieces than liquid.gdshader has room for")
	A[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	mesh.surface_set_material(0, from.surface_get_material(0))
	var mid := PackedVector3Array()
	var rad := PackedFloat32Array()
	for b in boxes:
		mid.append(b.get_center())
		rad.append((b.size.x + b.size.z) * 0.22)   # a little under half: they nestle
	return {"mesh": mesh, "mid": mid, "rad": rad}


## The cup `mi` is the liquid of, null if it is not one yet (--check).
func cup_of(mi: Node) -> Cup:
	for c in cups:
		if is_instance_valid(c.mi) and c.mi == mi:
			return c
	return null


## Where `n` really is in the world and which way is up as it is drawn, [Transform3D, Vector3]: what the keeper holds is drawn in the view's own
## space and moves as the eye does. Empty when it is out of sight or past FAR.
func ride(n: Node3D) -> Array:
	var cam := get_tree().root.get_camera_3d()
	if cam == null or not n.is_inside_tree() or not n.is_visible_in_tree():
		return []
	var eye := cam.get_global_transform_interpolated()
	var xf := n.get_global_transform_interpolated()
	if n.get_viewport().own_world_3d:
		var player := get_tree().get_first_node_in_group("player")
		var turn: Basis = player.hands._look if player and player.hands else Basis.IDENTITY   # held out level while you look down
		return [eye.orthonormalized() * xf, eye.basis.orthonormalized() * (turn * Vector3.UP)]
	return [] if xf.origin.distance_to(eye.origin) > FAR else [xf, Vector3.UP]


func _process(dt: float) -> void:
	if dt <= 0.0:
		return
	var cam := get_tree().root.get_camera_3d()
	var behind := _arm.follow(cam.get_global_transform_interpolated().origin, dt) if cam else Vector3.ZERO   # with no cup too, so one picked up on the move lies still
	if cups.is_empty():
		return
	_wave_wait -= dt
	cups = cups.filter(func(c): return is_instance_valid(c.mi))
	for c in cups:
		var r := ride(c.mi)
		if r.is_empty():
			c.reset()
			continue
		if c.mi.get_viewport().own_world_3d:
			r[0].origin += behind
			if _arm.jumped:
				c.reset()
		c.step(r[0], r[1], c.mi.global_basis.get_scale().y, minf(dt, 0.05))
		c.draw()
		# Only the keeper's open drinks. A tray sounds once, and a sustained wobble stays quiet.
		if c.mi.get_viewport().own_world_3d and c.K.r < 0.05:
			var wave := c.show.length() * float(c.K.r) / float(c.K.free)
			if wave < 0.15:
				c.sounding = false
			elif wave > 0.60 and not c.sounding:
				c.sounding = true
				if _wave_wait <= 0.0 and not GameState.ui_open:
					_wave_wait = 1.35
					Sfx.play("cup_wave", null, clampf(wave, 0.55, 0.9))
