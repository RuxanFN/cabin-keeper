extends Node
## `--check` for what moves in the inn when it is touched: a rocker goes on rocking and dies down, the keeper sits in it and gets
## up; the ball of yarn rolls, stays in the room, lays its thread and is wound up again; a mug goes off the table, lies on the
## floor and is set right; a split log's pieces end on the ground and are gathered; the woodpile settles back to where it was; a
## quilt shaken out ends as its own mesh. run() returns "" or why it failed.

var _inn: Node3D


func run(host: Node, player: Node3D, inn: Node3D) -> String:
	host.add_child(self)
	_inn = inn
	var g := GameState.g
	var n := GameState.n
	GameState.g = GameState.fresh_game()
	GameState.n = GameState.fresh_night()
	inn.dress.refresh()
	player.global_position = inn.to_global(Vector3(0.6, 0.05, 1.0))
	Engine.time_scale = 3.0
	var why := await _run(player)
	Engine.time_scale = 1.0
	GameState.g = g
	GameState.n = n
	inn.dress.refresh()
	for k: KnockOver in get_tree().get_nodes_in_group("knockables"):
		k.home()
	queue_free()
	return why


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _run(player: Node3D) -> String:
	var model: Node3D = _inn.get_node("Model")
	var rocks := get_tree().get_nodes_in_group("rockers").filter(func(r): return _inn.is_ancestor_of(r))
	if rocks.is_empty():   # the one on the porch is only in the mountain inn
		return "no rocking chair"
	for r: Rocking in rocks:
		var chair: Node3D = r.get_parent()
		var rest := chair.transform
		r.a = 0.0
		r.w = 0.5
		var most := 0.0
		for i in 60:
			r.step(1.0 / 60.0)
			most = maxf(most, absf(r.a))
			var foot := (rest.affine_inverse() * chair.transform) * Vector3(0, 0, Rocking.R * sin(r.a))   # where its runners meet the floor
			if absf(foot.y) > 0.03:
				return "%s's runners are %.3f m off the floor" % [chair.name, foot.y]
		if most < 0.08:
			return "%s hardly rocks (%.3f rad)" % [chair.name, most]
		for i in 1200:
			r.step(1.0 / 60.0)
		if absf(r.a) > 0.01:
			return "%s never stops rocking" % chair.name
	var r: Rocking = rocks[0]
	r._use(player)
	await _wait(0.5)
	if not player.seated or r._keeper == null:
		return "the keeper did not sit in the rocker"
	r.up()
	await _wait(0.2)
	if player.seated or absf(r.a) < 0.01:
		return "the rocker stopped dead as the keeper got up (%.3f rad)" % r.a

	var cat: Cat = _inn.get_node("Cat")
	var yarn := cat.yarn
	yarn.home()
	cat.pose = "sleep"
	cat.energy = 0.1
	yarn.roll(Vector3(2.2, 0, 1.4))
	await _wait(5.0)
	if yarn.st == "fly" or yarn.length() < 0.5:
		return "the yarn is %s with %.2f m of thread out" % [yarn.st, yarn.length()]
	if not Cat.BOUNDS.grow(0.1).has_point(Vector2(yarn.at.x, yarn.at.z)):
		return "the yarn rolled out of the room, to %s" % yarn.at
	yarn.wind_up()
	await _wait(3.0)
	if yarn.st != "floor" or yarn.length() > 0.0 or yarn.at.distance_to(YarnBall.HOME) > 0.1:
		return "the yarn was not wound up (%s, %.2f m, at %s)" % [yarn.st, yarn.length(), yarn.at]
	yarn.home()

	var all := get_tree().get_nodes_in_group("knockables")
	if all.size() < 14:
		return "only %d things can be knocked over" % all.size()
	for k: KnockOver in all:
		if k.size > 0.25 or k.size < 0.02:
			return "%s is %.2f m big" % [k.name, k.size]
	var mug: KnockOver = cat.standing_mug()
	var rest := mug.piece.global_transform
	mug.hit(Vector3(-0.2, 0, -2.4), mug.global_position)
	await _wait(3.0)
	var low := _inn.to_local(mug.global_position).y
	if low > 0.4 or low < 0.0:
		return "the mug pushed off the table is at %.2f m" % low
	if mug._use.label.call() == "":
		return "no prompt to set the mug right"
	mug.put_back()
	await _wait(0.8)
	if mug.loose or not mug.piece.global_transform.is_equal_approx(rest):
		return "the mug did not go back to its place"

	var chop = _inn.get_node("Chopping") if _inn.has_node("Chopping") else _inn.find_children("*", "", true, false).filter(func(q): return q.has_method("_start_split"))[0]
	chop._tumbled = false
	chop._start_split()
	await _wait(1.2)
	for p in chop._pieces:
		var y: float = p.body.position.y
		if y < 0.0 or y > 0.75:
			return "a split piece is %.2f m up" % y
	if not chop._tumbled:
		return "the split pieces never landed"
	await _wait(3.6)
	if not chop._pieces.is_empty():
		return "the split pieces were not gathered"

	var log0: Node3D = _inn.dress._pile[2]
	var was := log0.transform
	GameState.n["pile"] = 2
	_inn.dress.refresh()
	GameState.n["pile"] = 1
	_inn.dress.refresh()
	await _wait(0.1)
	if log0.transform.is_equal_approx(was):
		return "the woodpile does not stir"
	await _wait(3.0)
	if not log0.transform.is_equal_approx(was):
		return "the woodpile did not settle back"

	var q := SleeperQuilt.make(0, false)
	model.add_child(q)
	var own := q.mesh
	ClothFall.fall(q, SleeperQuilt.billow)
	if q.mesh == own or q.get_blend_shape_count() != 2:
		return "the quilt does not billow"
	await _wait(ClothFall.LAST + 0.5)
	var same := q.mesh == own
	q.queue_free()
	return "" if same else "the quilt never came to rest"
