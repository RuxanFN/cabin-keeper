extends RefCounted
## `--check` for what hangs (swing.gd): a hook that sets off leaves its lantern behind, it swings past when the hook stops and comes to
## rest, a board on chains swings one way only, nothing leans past its stop, wind holds it out, a knock reaches only what is near. And the cloth on people (cloth_sway.gd).


func run(tree: SceneTree) -> String:
	var g := Node3D.new()
	tree.root.add_child(g)
	var bad := _run(tree, g)
	g.free()
	return bad


func _hang(g: Node3D, opts: Dictionary) -> Swing:
	var n := Node3D.new()
	g.add_child(n)
	var s := Swing.hang(n, opts)
	s.set_process(false)
	return s


func _run(tree: SceneTree, g: Node3D) -> String:
	var s := _hang(g, {"length": 0.2, "most": 0.5})
	var x := 0.0
	var behind := 0.0
	var past := 0.0
	for i in 240:   # 2 s: a second at 3 m/s, then still
		var v := 3.0 if i < 60 else 0.0
		x += v / 60.0
		s.step(Transform3D(Basis.IDENTITY, Vector3(x, 2, 0)), Vector3.UP, 1.0 / 60.0)
		if s.lean.length() > 0.52:
			return "the lantern leans %.2f, past its stop" % s.lean.length()
		if i < 20:
			behind = minf(behind, s.lean.x)
		elif i > 60 and i < 90:
			past = maxf(past, s.lean.x)
	if behind > -0.1 or past < 0.1:
		return "the lantern hardly swings: %.2f setting off, %.2f on stopping" % [behind, past]
	for i in 900:
		s.step(Transform3D(Basis.IDENTITY, Vector3(x, 2, 0)), Vector3.UP, 1.0 / 60.0)
	if s.lean.length() > 0.004 or not s.get_parent().basis.is_equal_approx(Basis.IDENTITY):
		return "15 s later the lantern still leans %.3f" % s.lean.length()
	var board := _hang(g, {"length": 0.4, "axis": Vector3.RIGHT})
	board.step(Transform3D.IDENTITY, Vector3.UP, 1.0 / 60.0)
	board.push(Vector3(1, 0, 1))
	var most := Vector3.ZERO
	for i in 60:
		board.step(Transform3D.IDENTITY, Vector3.UP, 1.0 / 60.0)
		most = most.max(board.lean.abs())
	if most.z < 0.1 or most.x > 0.001:
		return "a board on chains swung %s" % most
	var was := Snowfall.wind
	Snowfall.wind = Vector2(4, 0)
	var blown := _hang(g, {"length": 0.2, "air": 0.3})
	var sum := 0.0
	for i in 600:
		blown.step(Transform3D.IDENTITY, Vector3.UP, 1.0 / 60.0)
		sum += blown.lean.x / 600.0
	Snowfall.wind = was
	if sum < 0.05:
		return "a 4 m/s wind leans it %.3f" % sum
	(board.get_parent() as Node3D).position = Vector3(6, 0, 0)
	Swing.knock(tree, Vector3(0, -0.2, 0), Vector3(1, 0, 0), 1.0)
	if blown._kick.x <= 0.5 or board._kick != Vector3.ZERO:
		return "a knock went astray (%s, %s)" % [blown._kick, board._kick]
	var bad := _loose(g)
	return bad if bad != "" else _cloth(g)


## Cookies on a plate: still they stay put, a hard start slides the top one farther than the one under it, a drop lifts them, and none leaves its room.
func _loose(g: Node3D) -> String:
	var plate := Node3D.new()
	g.add_child(plate)
	var two := []
	for i in 2:
		var c := MeshInstance3D.new()
		c.mesh = BoxMesh.new()
		c.mesh.size = Vector3(0.07, 0.01, 0.07)
		c.position.y = 0.01 * i
		plate.add_child(c)
		two.append(c)
	var l := Loose.fill(plate, two, {"give": 0.02, "grip": 0.5, "ranks": [0.5, 1.0]})
	l.set_process(false)
	var x := 0.0
	var most := [0.0, 0.0]
	var y := 1.0
	var high := 0.0
	for i in 260:
		var v := 2.5 if i >= 20 and i < 60 else 0.0
		x += v / 60.0
		if i > 200 and i < 212:
			y -= 0.03
		l.step(Transform3D(Basis.IDENTITY, Vector3(x, y, 0)), Vector3.UP, 1.0 / 60.0)
		for k in 2:
			most[k] = maxf(most[k], l.pieces[k].x.length())
		high = maxf(high, l.pieces[1].y)
		if i == 19 and most[1] > 0.0:
			return "a cookie crept on a plate that was still"
	if most[1] < 0.008 or most[1] <= most[0] or most[1] > 0.0201 or most[0] > 0.0101:
		return "the cookies slid %.4f and %.4f m" % most
	return "" if high > 0.0005 else "a dropped plate did not lift its cookies"


## A coat trails its wearer, swings on when they stop and hangs true again; the scarf never goes into the chest; every scarf has its own bone.
func _cloth(g: Node3D) -> String:
	for key: String in ClothSway.TAILS.keys() + ClothSway.TIPS.keys():
		if not ResourceLoader.exists("res://assets/models/tripo/%s.glb" % key):
			return "no one is called %s" % key
	var who := Guest.new()
	who.data = {"look": {"tripo": "pip", "coat": 0x8E3B35}, "key": "pip", "name": "pip"}
	g.add_child(who)
	who.build()
	var c: ClothSway = null
	for n in who.find_children("*", "", true, false):
		if n is TripoSkin:
			c = n.sway
	if c == null or c._scarf < 0 or c._tip < 0 or c._hems.size() != 2:
		return "Pip has no loose scarf, hem or bobble"
	var z := 0.0
	var back := 0.0
	var fore := 0.0
	for i in 240:   # walks off toward +z for a second, then stands
		z += 1.2 / 60.0 if i < 60 else 0.0
		c._swing(Transform3D(Basis.IDENTITY, Vector3(0, 0, z)), 1.0 / 60.0)
		if i < 60:
			back = minf(back, c.hem.y)
		else:
			fore = maxf(fore, c.hem.y)
		if c.hem.length() > 0.17 or c.tail.length() > 0.14 or c.tip.length() > 0.51:
			return "cloth swung past its stop: hem %s, scarf %s, bobble %s" % [c.hem, c.tail, c.tip]
	if back > -0.05 or fore < 0.01:
		return "the coat hardly moves: %.3f walking, %.3f on stopping" % [back, fore]
	if c.hem.length() + c.tip.length() + c.tail.length() > 0.02:
		return "3 s later the cloth still leans: hem %s, scarf %s, bobble %s" % [c.hem, c.tail, c.tip]
	return ""
