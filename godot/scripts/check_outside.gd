extends Node
## `--inn --check` (part `inn`) for what moves outside: the boughs give and come back, a snowball takes an icicle down and it is
## there again the next night, the telephone wires swing between their poles and not at them, and three rolled balls make a
## snowman that is still there after a load. run() returns "" or why it failed.

var _inn: Node3D


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_inn = inn
	var was := player.global_transform
	var men = GameState.g.get("snowmen", [])
	var why := await _run(player)
	var r: RollSnow = get_tree().get_first_node_in_group("roll_snow")
	for b in r.balls.duplicate():
		r._gone(b)
	GameState.g["snowmen"] = men
	r._load()
	player.global_transform = was
	queue_free()
	return why


func _run(player: Node3D) -> String:
	var sb := get_tree().get_first_node_in_group("snowballs") as Snowballs
	# the boughs
	var br := sb.brush
	br.set_physics_process(false)
	br._in = true
	for i in 60:
		br.step(1.0 / 60.0)
	var pressed := br.push
	br._in = false
	var past := 0.0
	for i in 240:
		br.step(1.0 / 60.0)
		past = minf(past, br.push)
	br.set_physics_process(true)
	if absf(pressed - 1.0) > 0.35 or past > -0.05 or br.push != 0.0:
		return "the boughs were pressed to %.2f, swung back to %.2f and ended at %.2f" % [pressed, past, br.push]
	# the icicles
	var ice: Icicles = null
	for n: Icicles in get_tree().get_nodes_in_group("icicles"):
		if n.get_parent().get_parent() == _inn or _inn.is_ancestor_of(n):
			ice = n
	if ice == null or ice.all.size() < 20:
		return "the inn has %d icicles to hit" % (ice.all.size() if ice else -1)
	var q: Dictionary = ice.all[0]
	var mid: Vector3 = q.root + Vector3.DOWN * q.len * 0.5
	if not Icicles.struck(get_tree(), mid + Vector3(0, 0, 0.5), mid - Vector3(0, 0, 0.5), Vector3(0, 0, -8)) or not q.off or ice.falling.is_empty():
		return "a snowball through an icicle at %s left it hanging" % mid
	await get_tree().create_timer(2.5).timeout
	if not ice.falling.is_empty() or ice.bits.is_empty():
		return "the icicle never shattered (%d falling, %d bits)" % [ice.falling.size(), ice.bits.size()]
	ice.again()
	if ice.all.any(func(o): return o.off):
		return "an icicle did not grow back"
	# the wires
	var w := get_tree().root.find_child("Look_wires", true, false) as MeshInstance3D
	if w:
		var A := w.mesh.surface_get_arrays(0)
		var uv = A[Mesh.ARRAY_TEX_UV2]
		if uv == null or uv.size() != A[Mesh.ARRAY_VERTEX].size():
			return "the telephone wires hang dead still"
		for s in uv.size() / Wires.SPAN:
			var low := 1.0
			var high := 0.0
			for i in Wires.SPAN:
				low = minf(low, uv[s * Wires.SPAN + i].x)
				high = maxf(high, uv[s * Wires.SPAN + i].x)
			if low > 0.02 or high < 0.95:
				return "wire span %d swings %.2f at its pole and %.2f in the middle" % [s, low, high]
	# the snowman
	var r := sb.roll
	player.global_position = _inn.to_global(Vector3(-6.5, 0.4, 11.0))
	var made := []
	for k in 3:
		var at := _inn.to_global(Vector3(-5.0 + k * 0.7, 0, 9.0))
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2, at + Vector3.DOWN * 2)
		var b := r.set_down(player.get_world_3d().direct_space_state.intersect_ray(ray).position)
		await get_tree().physics_frame
		var from: Vector3 = b.body.global_position
		var small: float = b.r
		for i in [300, 180, 60][k]:
			r.roll(b, _inn.global_basis * Vector3(0.02 * cos(i * 0.05), 0, 0.02 * sin(i * 0.05)))
		if b.r <= small + 0.01 or b.body.global_position.distance_to(from) < 0.02:
			return "ball %d rolled from %s to %s and is %.2f m big" % [k, from, b.body.global_position, b.r]
		if k > 0:
			b.body.global_position = made[0].body.global_position + Vector3(0.8, 0, 0)
			if r.place_for(b) == null:
				return "ball %d (%.2f m) has nowhere to go" % [k, b.r]
			r._lift(b)
			await get_tree().create_timer(0.9).timeout
		made.append(b)
	if not made[2].whole or r._level(made[2]) != 2:
		return "three balls did not make a snowman"
	if GameState.g.get("snowmen", []).size() != 3:
		return "the snowman was saved as %s" % [GameState.g.get("snowmen")]
	for b in r.balls.duplicate():
		r._gone(b)
	r._load()
	if r.balls.size() != 3 or not r.balls[2].whole:
		return "the snowman was not there after a load"
	return ""
