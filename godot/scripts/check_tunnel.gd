extends Node
## `-- --inn --check --only tunnel`: the cellar's tunnel (cellar_tunnel.gd). Nothing stands in it from the arch to the hollow in the woods, and the yard's snow
## is open where it comes up; on foot through the arch and out at the falls; the cart out with a steady beat and home without one, its speed and its stops;
## the icicles fall once; Ada's trunk pays once; the cellar knows when you are in it. Called by world.gd, in the real yard; run() returns "" or why it failed.

var _p: CharacterBody3D
var _inn: Node3D
var _t: CellarTunnel


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_p = player
	_inn = inn
	_t = Cellar.inst.tunnel if Cellar.inst else null
	if _t == null:
		return "no tunnel"
	var g: Dictionary = GameState.g
	var n: Dictionary = GameState.n
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	GameState.g.erase("wake")
	var why := await _run()
	for a in ["forward", "back"]:
		Input.action_release(a)
	_t.auto = 0.0
	Engine.time_scale = 1.0
	if _t.aboard:
		_t.leave()
	GameState.g = g
	GameState.n = n
	GameState.ui_open = false
	queue_free()
	return why


func _put(at: Vector3) -> void:
	_p.global_position = _inn.to_global(at)
	_p.velocity = Vector3.ZERO
	_p.reset_physics_interpolation()


func _ticks(k: int) -> void:
	for i in k:
		await get_tree().physics_frame


## On your own feet from `from` to `to` m along (a side step of `off`), steering as anyone would. "" or where you stuck.
func _walk(from: float, to: float, off: float) -> String:
	_put(TunnelWay.at(from) + TunnelWay.right(from) * off + Vector3.UP * 0.08)
	await _ticks(4)
	Input.action_press("forward")
	var dir := signf(to - from)
	var till := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < till:
		var q := _inn.to_local(_p.global_position)
		var at := TunnelWay.near(q).x
		if (to - at) * dir <= 0.3:
			Input.action_release("forward")
			return ""
		if q.y < TunnelWay.at(at).y - 0.5:
			Input.action_release("forward")
			return "fell through the floor %.1f m along, at %s" % [at, q]
		var aim := TunnelWay.at(at + dir * 1.2) + TunnelWay.right(at + dir * 1.2) * off - q
		_p.rotation.y = _inn.global_rotation.y + atan2(-aim.x, -aim.z)
		await get_tree().physics_frame
	Input.action_release("forward")
	return "stuck on foot at %s, %.1f m along" % [_inn.to_local(_p.global_position), TunnelWay.near(_inn.to_local(_p.global_position)).x]


func _ride(beat: float) -> Array:   # [s it took, its top speed]
	_t.auto = beat
	var took := 0.0
	var top := 0.0
	while _t.aboard and took < 120.0:
		await get_tree().physics_frame
		took += get_physics_process_delta_time()
		top = maxf(top, _t.speed)
	return [took, top]


func _run() -> String:
	# ---- room to stand in, all the way, and no snow in it
	_put(Vector3(0, 0.05, 0.5))
	await _ticks(3)
	var space := _p.get_world_3d().direct_space_state
	var head := SphereShape3D.new()
	head.radius = 0.28
	var s := 1.2
	while s < 59.0:   # from there the middle runs into the big ice: the way out is beside it, and _walk goes it
		for off in ([0.0] if s < 2.0 else [-0.9, 0.0, 0.9] if s < 48.0 or s > 54.0 else [-0.6, 0.0, 0.6]):   # the rocks' arch has rounder shoulders
			for h in [0.5, 1.1, 1.7]:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = head
				q.transform.origin = _inn.to_global(TunnelWay.at(s) + TunnelWay.right(s) * off + Vector3.UP * h)
				for hit in space.intersect_shape(q, 4):
					if _t.cart.is_ancestor_of(hit.collider) or hit.collider == _t._thin_wall or s > 53.0 and hit.collider.name == "Buffer_col":   # the end stop: you walk round it, as the walks below do
						continue
					if s > 53.5 and (_t.is_ancestor_of(hit.collider) or off >= 0.0):   # the buffer, the trunk, and the falls themselves
						continue
					return "%s is in the tunnel %.1f m along, %.1f m aside, %.1f m up" % [hit.collider.get_path(), s, off, h]
		s += 0.4
	var over := 0
	s = 2.0   # under the ground for the snow, the sky and the sounds, standing or sitting, all the way
	while s < 57.0:
		if not TunnelWay.inside(TunnelWay.at(s) + Vector3.UP * 1.72):
			return "%.1f m along it counts as out of doors" % s
		s += 0.5
	for o in [Vector3(-39.0, 1.9, -7.4), Vector3(-30.0, 2.6, -4.5), Vector3(0, 1.0, 0)]:
		if TunnelWay.inside(o):
			return "out in the yard at %s it counts as the tunnel" % o
	s = 1.5   # up on the snow over it you are out of doors, and no earth of it shows there
	while s < TunnelWay.ROCKS - 1.0:
		for off: float in [-1.5, 0.0, 1.5]:
			var o := TunnelWay.at(s) + TunnelWay.right(s) * off
			var w := _inn.to_global(o)
			var top := SnowTrails.inst.ground_at(w.x, w.z)
			if is_nan(top):
				continue
			over += 1
			var q := _inn.to_local(Vector3(w.x, top, w.z))
			if TunnelWay.inside(q):
				return "standing on the snow at %s it counts as the tunnel" % q
			if minf(o.y + 2.78, CellarTunnel.EARTH_TOP) > q.y - 0.05:
				return "the earth over the tunnel shows in the snow at %s" % q
		s += 0.5
	if over < 60:
		return "only %d spots of snow over the tunnel" % over
	# ---- no lantern hangs from nothing: wood just over every chain
	for c in _inn.find_children("Chain*", "MultiMeshInstance3D", true, false):
		var top: Vector3 = c.get_meta("top")
		if not _wood_over(top):
			return "a lantern's chain ends in the air at %s" % top
	# ---- in by the arch, with the icicles still up at the other end
	_put(Vector3(-2.15, Cellar.FLOOR + 0.03, 1.6))
	await _ticks(6)
	if not Cellar.inst.down or not _t.run.visible and not await _seen():
		return "at the foot of the stairs the tunnel is not there to see"
	var bad := await _walk(0.4, 7.0, 0.85)   # past the cart
	if bad != "":
		return "through the arch: " + bad
	# ---- the cart, out
	if _t._cart_label() != "E: Ride":
		return "the cart offers '%s'" % _t._cart_label()
	GameState.n["treat"] = {"k": "cider", "left": 2, "q": "good"}
	_t.board(_p)
	if _t.aboard:
		return "you pump with two mugs in your hands"
	GameState.n["treat"] = null
	_t.board(_p)
	if not _t.aboard or not _p.seated or _t.way != 1.0:
		return "the cart does not take you"
	Engine.time_scale = 2.0
	var r := await _ride(3.0)
	if _t.aboard or absf(_t.s - CellarTunnel.END) > 0.1 or r[0] < 12.0 or r[0] > 32.0 or r[1] < 3.0:
		return "the ride out took %.1f s, at most %.1f m/s, and ended %.1f m along" % [r[0], r[1], _t.s]
	print("TUNNEL out in %.1f s, top %.1f m/s, %d strokes" % [r[0], r[1], _t.strokes])
	if _p.seated or not TunnelWay.inside(_inn.to_local(_p.global_position)):
		return "the cart let you off at %s" % _inn.to_local(_p.global_position)
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.8).timeout
	if not GameState.g.get("tunnelOpen", false) or not _t._thin_wall.get_child(0).disabled:
		return "the icicles still hang"
	# ---- Ada's trunk
	if _t.photo.visible:
		return "her picture hangs in the cabin before you have found it"
	_t.open_trunk()
	if not GameState.g.get("tunnelTrunk", false) or not _t.photo.visible or _t.lamps.size() != 2 or not _t.lamps[0].visible:
		return "the trunk gave nothing"
	# ---- out into the woods and in again, on foot
	bad = await _walk(54.6, 60.6, -1.45)
	if bad != "":
		return "out past the falls: " + bad
	await _ticks(8)
	if Cellar.inst.down or _p.cam.environment != null:
		return "out in the woods, the cellar still thinks you are in it"
	bad = await _walk(60.4, 54.6, -1.45)
	if bad != "":
		return "in past the falls: " + bad
	await _ticks(8)
	if not Cellar.inst.down:
		return "in from the woods, the cellar does not know"
	bad = await _walk(51.5, 42.0, 0.9)   # from the rocks into the built part
	if bad != "":
		return "down into the tunnel: " + bad
	# ---- home, without touching the lever
	_put(TunnelWay.at(51.5) + Vector3.UP * 0.1)
	_t.board(_p)
	if _t.way != -1.0:
		return "from the falls the cart goes on into the rock"
	Engine.time_scale = 3.0
	r = await _ride(0.0)
	Engine.time_scale = 1.0
	if absf(_t.s - CellarTunnel.START) > 0.1 or r[0] > 75.0:
		return "left to itself the cart took %.1f s home and stopped %.1f m along" % [r[0], _t.s]
	print("TUNNEL home by itself in %.1f s" % r[0])
	return ""


## Is there a beam's underside within 3 cm of this point of the inn's space?
func _wood_over(p: Vector3) -> bool:
	for mi: MeshInstance3D in InnDress.meshes(_t.run) + InnDress.meshes(Cellar.inst.room):
		if not (String(mi.name).begins_with("Tunnel_") or mi.name == &"Ceiling"):
			continue
		var faces := mi.mesh.get_faces()
		var to := (_inn.global_transform.affine_inverse() * mi.global_transform)
		for i in range(0, faces.size(), 3):
			var a := to * faces[i]
			if absf(a.x - p.x) > 3.5 or absf(a.z - p.z) > 3.5:
				continue
			var hit = Geometry3D.ray_intersects_triangle(p - Vector3.UP * 0.04, Vector3.UP, a, to * faces[i + 1], to * faces[i + 2])
			if hit != null and hit.y - p.y < 0.03:
				return true
	return false


func _seen() -> bool:
	await get_tree().create_timer(0.3).timeout
	return _t.run.visible
